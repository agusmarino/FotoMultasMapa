import 'dart:convert';

import 'package:connectivity_plus/connectivity_plus.dart';

import '../../domain/models/camera.dart';
import '../../domain/models/camera_report.dart';
import '../../domain/repositories/camera_repository.dart';
import '../local/local_database.dart';
import '../local/seed_loader.dart';
import '../remote/supabase_camera_datasource.dart';

class OfflineFirstCameraRepository implements CameraRepository {
  OfflineFirstCameraRepository({
    required LocalDatabase localDb,
    required SeedLoader seedLoader,
    SupabaseCameraDatasource? remote,
  })  : _localDb = localDb,
        _seedLoader = seedLoader,
        _remote = remote;

  static const String _lastSyncKey = 'last_sync_at';

  final LocalDatabase _localDb;
  final SeedLoader _seedLoader;
  final SupabaseCameraDatasource? _remote;

  @override
  Future<void> initialize() async {
    await _seedLoader.ensureSeeded();
  }

  @override
  Future<List<Camera>> getApprovedCameras() {
    return _localDb.getApprovedCameras();
  }

  @override
  Future<List<Camera>> getPendingCameras() async {
    final localPending = await _localDb.getPendingCameras();
    final remote = _remote;
    if (remote == null || !(await _hasNetwork())) {
      return localPending;
    }

    try {
      final remotePending = await remote.fetchPendingCameras();
      await _localDb.upsertCameras(remotePending);
      final byId = <String, Camera>{
        for (final cam in localPending) cam.id: cam,
        for (final cam in remotePending) cam.id: cam,
      };
      return byId.values.toList(growable: false);
    } catch (_) {
      return localPending;
    }
  }

  @override
  Future<int> getPendingOfflineCount() {
    return _localDb.countPendingSubmissions();
  }

  @override
  Future<SyncResult> syncWithRemote() async {
    final remote = _remote;
    if (remote == null) {
      return const SyncResult(
        downloadedCount: 0,
        uploadedCount: 0,
        isOnline: false,
      );
    }

    final online = await _hasNetwork();
    if (!online) {
      return const SyncResult(
        downloadedCount: 0,
        uploadedCount: 0,
        isOnline: false,
      );
    }

    try {
      final uploaded = await _flushPendingSubmissions(remote);
      final lastSyncRaw = await _localDb.getSyncMeta(_lastSyncKey);
      final since = lastSyncRaw != null ? DateTime.tryParse(lastSyncRaw) : null;

      final deltas = await remote.fetchDelta(since: since);
      final activeOrUpdated = <Camera>[];
      final deletedIds = <String>[];

      for (final cam in deltas) {
        if (cam.deletedAt != null) {
          deletedIds.add(cam.id);
        } else {
          activeOrUpdated.add(cam);
        }
      }

      await _localDb.upsertCameras(activeOrUpdated);
      await _localDb.deleteCamerasByIds(deletedIds);

      if (deltas.isNotEmpty) {
        final maxUpdated = deltas
            .map((c) => c.updatedAt)
            .reduce((a, b) => a.isAfter(b) ? a : b);
        await _localDb.setSyncMeta(
          _lastSyncKey,
          maxUpdated.toUtc().toIso8601String(),
        );
      } else if (since == null) {
        await _localDb.setSyncMeta(
          _lastSyncKey,
          DateTime.now().toUtc().toIso8601String(),
        );
      }

      return SyncResult(
        downloadedCount: deltas.length,
        uploadedCount: uploaded,
        isOnline: true,
      );
    } catch (e) {
      return SyncResult(
        downloadedCount: 0,
        uploadedCount: 0,
        isOnline: true,
        errorMessage: e.toString(),
      );
    }
  }

  @override
  Future<Camera> submitCameraSuggestion(
    Camera camera, {
    required bool autoApprove,
  }) async {
    final prepared = camera.copyWith(
      moderationStatus:
          autoApprove ? ModerationStatus.approved : ModerationStatus.pending,
      verifiedAt: autoApprove ? DateTime.now().toUtc() : null,
      isSynced: false,
    );

    final remote = _remote;
    if (remote != null && await _hasNetwork()) {
      try {
        final saved = await remote.insertCamera(prepared);
        await _localDb.upsertCameras([saved]);
        return saved;
      } catch (_) {
        // Si falla la red/servidor, encolamos para reintentar luego.
      }
    }

    await _localDb.upsertCameras([prepared]);
    await _localDb.enqueuePendingSubmission(
      prepared.id,
      jsonEncode(prepared.toJson(forInsert: true)),
    );
    return prepared;
  }

  @override
  Future<Camera> approveCamera(Camera camera) async {
    final remote = _remote;
    if (remote != null && await _hasNetwork()) {
      try {
        final approved = await remote.approveCamera(camera.id);
        await _localDb.upsertCameras([approved]);
        await _localDb.removePendingSubmission(camera.id);
        return approved;
      } catch (_) {
        // Fallback local si solo está operando en modo offline
      }
    }

    final localApproved = camera.copyWith(
      moderationStatus: ModerationStatus.approved,
      reviewedAt: DateTime.now().toUtc(),
      verifiedAt: camera.verifiedAt ?? DateTime.now().toUtc(),
      updatedAt: DateTime.now().toUtc(),
    );
    await _localDb.upsertCameras([localApproved]);
    await _localDb.removePendingSubmission(camera.id);
    return localApproved;
  }

  @override
  Future<void> rejectCamera(String cameraId, {String? reason}) async {
    final remote = _remote;
    if (remote != null && await _hasNetwork()) {
      await remote.rejectCamera(cameraId, reason: reason);
    }
    await _localDb.deleteCamerasByIds([cameraId]);
    await _localDb.removePendingSubmission(cameraId);
  }

  @override
  Future<Camera> updateCamera(Camera camera) async {
    final remote = _remote;
    if (remote != null && await _hasNetwork()) {
      final updated = await remote.updateCamera(camera);
      await _localDb.upsertCameras([updated]);
      return updated;
    }
    final localUpdated = camera.copyWith(updatedAt: DateTime.now().toUtc());
    await _localDb.upsertCameras([localUpdated]);
    return localUpdated;
  }

  @override
  Future<int?> confirmCamera(String cameraId) async {
    final remote = _remote;
    if (remote == null || !(await _hasNetwork())) {
      return null;
    }
    final newCount = await remote.confirmCamera(cameraId);
    final all = await _localDb.getApprovedCameras();
    for (final cam in all) {
      if (cam.id == cameraId) {
        await _localDb.upsertCameras([
          cam.copyWith(confirmationsCount: newCount),
        ]);
        break;
      }
    }
    return newCount;
  }

  @override
  Future<void> reportCamera(CameraReport report) async {
    final remote = _remote;
    if (remote == null) {
      throw StateError(
        'Modo offline sin Supabase configurado: conectá Supabase para enviar reportes.',
      );
    }
    await remote.insertReport(report);
  }

  Future<int> _flushPendingSubmissions(SupabaseCameraDatasource remote) async {
    final pendingRows = await _localDb.getPendingSubmissions();
    var uploaded = 0;

    for (final row in pendingRows) {
      final id = row['id'] as String;
      final payloadRaw = row['payload_json'] as String;
      try {
        final decoded = jsonDecode(payloadRaw) as Map<String, dynamic>;
        final cam = Camera.fromJson(decoded, isSynced: false);
        final saved = await remote.insertCamera(cam);
        await _localDb.upsertCameras([saved]);
        await _localDb.removePendingSubmission(id);
        uploaded++;
      } catch (_) {
        // Se conserva en la cola para un próximo reintento.
      }
    }
    return uploaded;
  }

  Future<bool> _hasNetwork() async {
    final results = await Connectivity().checkConnectivity();
    return results.any((r) => r != ConnectivityResult.none);
  }
}

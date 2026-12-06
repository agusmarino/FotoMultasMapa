import 'package:supabase_flutter/supabase_flutter.dart';

import '../../domain/models/camera.dart';
import '../../domain/models/camera_report.dart';

class SupabaseCameraDatasource {
  SupabaseCameraDatasource(this._client);

  final SupabaseClient _client;

  Future<List<Camera>> fetchDelta({DateTime? since}) async {
    final response = await _client.rpc(
      'get_cameras_delta',
      params: {'p_since': since?.toUtc().toIso8601String()},
    );
    final rows = response as List<dynamic>;
    return rows
        .whereType<Map<String, dynamic>>()
        .map((row) => Camera.fromJson(row, isSynced: true))
        .toList(growable: false);
  }

  Future<List<Camera>> fetchPendingCameras() async {
    final rows = await _client
        .from('cameras')
        .select()
        .eq('moderation_status', ModerationStatus.pending.dbValue)
        .isFilter('deleted_at', null)
        .order('created_at', ascending: false);

    return (rows as List<dynamic>)
        .whereType<Map<String, dynamic>>()
        .map((row) => Camera.fromJson(row, isSynced: true))
        .toList(growable: false);
  }

  Future<Camera> insertCamera(Camera camera) async {
    final row = await _client
        .from('cameras')
        .insert(camera.toJson(forInsert: true))
        .select()
        .single();
    return Camera.fromJson(row, isSynced: true);
  }

  Future<Camera> updateCamera(Camera camera) async {
    final payload = camera.toJson(forInsert: true)
      ..remove('id')
      ..remove('submitted_by');
    final row = await _client
        .from('cameras')
        .update(payload)
        .eq('id', camera.id)
        .select()
        .single();
    return Camera.fromJson(row, isSynced: true);
  }

  Future<Camera> approveCamera(String cameraId) async {
    final response = await _client.rpc(
      'approve_camera',
      params: {'p_camera_id': cameraId},
    );
    return Camera.fromJson(response as Map<String, dynamic>, isSynced: true);
  }

  Future<void> rejectCamera(String cameraId, {String? reason}) async {
    await _client.rpc(
      'reject_camera',
      params: {
        'p_camera_id': cameraId,
        'p_reason': reason,
      },
    );
  }

  Future<int> confirmCamera(String cameraId) async {
    final count = await _client.rpc(
      'confirm_camera',
      params: {'p_camera_id': cameraId},
    );
    return (count as num).toInt();
  }

  Future<void> insertReport(CameraReport report) async {
    await _client.from('camera_reports').insert(report.toJson());
  }

  Future<String> fetchUserRole(String userId) async {
    final row = await _client
        .from('profiles')
        .select('role')
        .eq('id', userId)
        .maybeSingle();
    return (row?['role'] as String?) ?? 'user';
  }
}

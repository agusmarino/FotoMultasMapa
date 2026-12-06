import '../models/camera.dart';
import '../models/camera_report.dart';

class SyncResult {
  const SyncResult({
    required this.downloadedCount,
    required this.uploadedCount,
    required this.isOnline,
    this.errorMessage,
  });

  final int downloadedCount;
  final int uploadedCount;
  final bool isOnline;
  final String? errorMessage;
}

abstract class CameraRepository {
  Future<void> initialize();

  Future<List<Camera>> getApprovedCameras();

  Future<List<Camera>> getPendingCameras();

  Future<int> getPendingOfflineCount();

  Future<SyncResult> syncWithRemote();

  Future<Camera> submitCameraSuggestion(
    Camera camera, {
    required bool autoApprove,
  });

  Future<Camera> approveCamera(Camera camera);

  Future<void> rejectCamera(String cameraId, {String? reason});

  Future<Camera> updateCamera(Camera camera);

  Future<int?> confirmCamera(String cameraId);

  Future<void> reportCamera(CameraReport report);
}

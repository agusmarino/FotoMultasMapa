import 'camera.dart';

class CameraFilter {
  const CameraFilter({
    this.query = '',
    this.type,
    this.province,
    this.locality,
    this.onlyActive = false,
  });

  final String query;
  final CameraType? type;
  final String? province;
  final String? locality;
  final bool onlyActive;

  CameraFilter copyWith({
    String? query,
    CameraType? type,
    bool clearType = false,
    String? province,
    bool clearProvince = false,
    String? locality,
    bool clearLocality = false,
    bool? onlyActive,
  }) {
    return CameraFilter(
      query: query ?? this.query,
      type: clearType ? null : (type ?? this.type),
      province: clearProvince ? null : (province ?? this.province),
      locality: clearLocality ? null : (locality ?? this.locality),
      onlyActive: onlyActive ?? this.onlyActive,
    );
  }

  bool matches(Camera camera) {
    if (onlyActive && camera.status != CameraStatus.activa) {
      return false;
    }
    if (type != null && camera.type != type) {
      return false;
    }
    if (province != null && province!.isNotEmpty && camera.province != province) {
      return false;
    }
    if (locality != null && locality!.isNotEmpty && camera.locality != locality) {
      return false;
    }
    final trimmed = query.trim().toLowerCase();
    if (trimmed.isNotEmpty && !camera.searchableText.contains(trimmed)) {
      return false;
    }
    return true;
  }
}

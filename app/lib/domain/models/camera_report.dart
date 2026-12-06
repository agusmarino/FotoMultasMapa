enum CameraReportType {
  confirmActive('confirm_active', 'Confirmar activa'),
  removed('removed', 'Ya no está / removida'),
  wrongSpeed('wrong_speed', 'Velocidad máxima incorrecta'),
  wrongLocation('wrong_location', 'Ubicación incorrecta'),
  wrongType('wrong_type', 'Tipo de control incorrecto'),
  other('other', 'Otro detalle');

  const CameraReportType(this.dbValue, this.label);

  final String dbValue;
  final String label;
}

class CameraReport {
  const CameraReport({
    required this.cameraId,
    required this.reportType,
    this.comment,
    this.suggestedSpeedKmh,
    this.reportedBy,
  });

  final String cameraId;
  final CameraReportType reportType;
  final String? comment;
  final int? suggestedSpeedKmh;
  final String? reportedBy;

  Map<String, dynamic> toJson() {
    return {
      'camera_id': cameraId,
      'report_type': reportType.dbValue,
      'comment': comment,
      'suggested_speed_kmh': suggestedSpeedKmh,
      if (reportedBy != null) 'reported_by': reportedBy,
    };
  }
}

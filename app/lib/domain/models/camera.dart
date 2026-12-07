import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:latlong2/latlong.dart';

import '../../core/theme/app_theme.dart';

enum CameraType {
  radarVelocidad('radar_velocidad', 'Radar de velocidad', Icons.speed),
  semaforo('semaforo', 'Semáforo', Icons.traffic),
  fotomultaMixta('fotomulta_mixta', 'Fotomulta mixta', Icons.camera_alt),
  sendaPeatonal('senda_peatonal', 'Senda peatonal', Icons.directions_walk),
  carrilExclusivo('carril_exclusivo', 'Carril exclusivo', Icons.directions_bus),
  otro('otro', 'Otro control', Icons.videocam);

  const CameraType(this.dbValue, this.label, this.icon);

  final String dbValue;
  final String label;
  final IconData icon;

  Color get color {
    switch (this) {
      case CameraType.radarVelocidad:
        return AppColors.radarAmber;
      case CameraType.semaforo:
        return AppColors.semaforoRed;
      case CameraType.fotomultaMixta:
        return AppColors.mixtaViolet;
      case CameraType.sendaPeatonal:
        return AppColors.sendaCyan;
      case CameraType.carrilExclusivo:
        return AppColors.carrilTeal;
      case CameraType.otro:
        return AppColors.otherSlate;
    }
  }

  static CameraType fromDb(String? value) {
    for (final t in CameraType.values) {
      if (t.dbValue == value) return t;
    }
    return CameraType.otro;
  }
}

enum CameraStatus {
  activa('activa', 'Activa'),
  inactiva('inactiva', 'Inactiva'),
  enMantenimiento('en_mantenimiento', 'En mantenimiento');

  const CameraStatus(this.dbValue, this.label);

  final String dbValue;
  final String label;

  static CameraStatus fromDb(String? value) {
    for (final s in CameraStatus.values) {
      if (s.dbValue == value) return s;
    }
    return CameraStatus.activa;
  }
}

enum CameraDirection {
  ascendente('ascendente', 'Ascendente'),
  descendente('descendente', 'Descendente'),
  ambos('ambos', 'Ambos sentidos'),
  todos('todos', 'Todos los sentidos'),
  unico('unico', 'Sentido único');

  const CameraDirection(this.dbValue, this.label);

  final String dbValue;
  final String label;

  static CameraDirection fromDb(String? value) {
    for (final d in CameraDirection.values) {
      if (d.dbValue == value) return d;
    }
    return CameraDirection.todos;
  }
}

enum ModerationStatus {
  pending('pending', 'Pendiente'),
  approved('approved', 'Aprobada'),
  rejected('rejected', 'Rechazada');

  const ModerationStatus(this.dbValue, this.label);

  final String dbValue;
  final String label;

  static ModerationStatus fromDb(String? value) {
    for (final m in ModerationStatus.values) {
      if (m.dbValue == value) return m;
    }
    return ModerationStatus.pending;
  }
}

class Camera {
  const Camera({
    required this.id,
    this.legacyId,
    this.legacyDupId,
    required this.type,
    required this.status,
    required this.moderationStatus,
    required this.lat,
    required this.lng,
    required this.province,
    this.department,
    required this.locality,
    this.neighborhood,
    required this.address,
    this.route,
    this.kilometer,
    this.maxSpeedKmh,
    required this.direction,
    this.directionDetail,
    this.headingDeg,
    required this.source,
    this.equipmentSeries = const [],
    this.trafficLightCode,
    this.notes,
    this.confirmationsCount = 0,
    this.submittedBy,
    this.reviewedBy,
    this.reviewedAt,
    this.rejectionReason,
    this.verifiedAt,
    required this.createdAt,
    required this.updatedAt,
    this.deletedAt,
    this.isSynced = true,
  });

  final String id;
  final String? legacyId;
  final String? legacyDupId;
  final CameraType type;
  final CameraStatus status;
  final ModerationStatus moderationStatus;
  final double lat;
  final double lng;
  final String province;
  final String? department;
  final String locality;
  final String? neighborhood;
  final String address;
  final String? route;
  final double? kilometer;
  final int? maxSpeedKmh;
  final CameraDirection direction;
  final String? directionDetail;
  final int? headingDeg;
  final String source;
  final List<String> equipmentSeries;
  final String? trafficLightCode;
  final String? notes;
  final int confirmationsCount;
  final String? submittedBy;
  final String? reviewedBy;
  final DateTime? reviewedAt;
  final String? rejectionReason;
  final DateTime? verifiedAt;
  final DateTime createdAt;
  final DateTime updatedAt;
  final DateTime? deletedAt;
  final bool isSynced;

  LatLng get latLng => LatLng(lat, lng);

  String get displaySubtitle => subtitle();

  String subtitle({bool includeSpeed = true}) {
    final parts = <String>[type.label, locality];
    if (province != 'Buenos Aires' || locality.isEmpty) {
      parts.add(province);
    }
    if (includeSpeed && maxSpeedKmh != null) {
      parts.add('Máx $maxSpeedKmh km/h');
    }
    return parts.join(' · ');
  }

  String get searchableText => [
        legacyId ?? '',
        address,
        province,
        department ?? '',
        locality,
        neighborhood ?? '',
        route ?? '',
        directionDetail ?? '',
        source,
        equipmentSeries.join(' '),
        trafficLightCode ?? '',
      ].join(' ').toLowerCase();

  Camera copyWith({
    String? id,
    String? legacyId,
    String? legacyDupId,
    CameraType? type,
    CameraStatus? status,
    ModerationStatus? moderationStatus,
    double? lat,
    double? lng,
    String? province,
    String? department,
    String? locality,
    String? neighborhood,
    String? address,
    String? route,
    double? kilometer,
    int? maxSpeedKmh,
    CameraDirection? direction,
    String? directionDetail,
    int? headingDeg,
    String? source,
    List<String>? equipmentSeries,
    String? trafficLightCode,
    String? notes,
    int? confirmationsCount,
    String? submittedBy,
    String? reviewedBy,
    DateTime? reviewedAt,
    String? rejectionReason,
    DateTime? verifiedAt,
    DateTime? createdAt,
    DateTime? updatedAt,
    DateTime? deletedAt,
    bool? isSynced,
  }) {
    return Camera(
      id: id ?? this.id,
      legacyId: legacyId ?? this.legacyId,
      legacyDupId: legacyDupId ?? this.legacyDupId,
      type: type ?? this.type,
      status: status ?? this.status,
      moderationStatus: moderationStatus ?? this.moderationStatus,
      lat: lat ?? this.lat,
      lng: lng ?? this.lng,
      province: province ?? this.province,
      department: department ?? this.department,
      locality: locality ?? this.locality,
      neighborhood: neighborhood ?? this.neighborhood,
      address: address ?? this.address,
      route: route ?? this.route,
      kilometer: kilometer ?? this.kilometer,
      maxSpeedKmh: maxSpeedKmh ?? this.maxSpeedKmh,
      direction: direction ?? this.direction,
      directionDetail: directionDetail ?? this.directionDetail,
      headingDeg: headingDeg ?? this.headingDeg,
      source: source ?? this.source,
      equipmentSeries: equipmentSeries ?? this.equipmentSeries,
      trafficLightCode: trafficLightCode ?? this.trafficLightCode,
      notes: notes ?? this.notes,
      confirmationsCount: confirmationsCount ?? this.confirmationsCount,
      submittedBy: submittedBy ?? this.submittedBy,
      reviewedBy: reviewedBy ?? this.reviewedBy,
      reviewedAt: reviewedAt ?? this.reviewedAt,
      rejectionReason: rejectionReason ?? this.rejectionReason,
      verifiedAt: verifiedAt ?? this.verifiedAt,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      deletedAt: deletedAt ?? this.deletedAt,
      isSynced: isSynced ?? this.isSynced,
    );
  }

  factory Camera.fromJson(Map<String, dynamic> json, {bool isSynced = true}) {
    final seriesRaw = json['equipment_series'];
    final List<String> series;
    if (seriesRaw is List) {
      series = seriesRaw.map((e) => e.toString()).toList(growable: false);
    } else if (seriesRaw is String && seriesRaw.isNotEmpty) {
      final decoded = jsonDecode(seriesRaw);
      series = decoded is List
          ? decoded.map((e) => e.toString()).toList(growable: false)
          : const [];
    } else {
      series = const [];
    }

    return Camera(
      id: json['id'] as String,
      legacyId: json['legacy_id'] as String?,
      legacyDupId: json['legacy_dup_id'] as String?,
      type: CameraType.fromDb(json['type'] as String?),
      status: CameraStatus.fromDb(json['status'] as String?),
      moderationStatus:
          ModerationStatus.fromDb(json['moderation_status'] as String?),
      lat: (json['lat'] as num).toDouble(),
      lng: (json['lng'] as num).toDouble(),
      province: (json['province'] as String?) ?? 'Buenos Aires',
      department: json['department'] as String?,
      locality: (json['locality'] as String?) ?? '',
      neighborhood: json['neighborhood'] as String?,
      address: (json['address'] as String?) ?? '',
      route: json['route'] as String?,
      kilometer: (json['kilometer'] as num?)?.toDouble(),
      maxSpeedKmh: (json['max_speed_kmh'] as num?)?.toInt(),
      direction: CameraDirection.fromDb(json['direction'] as String?),
      directionDetail: json['direction_detail'] as String?,
      headingDeg: (json['heading_deg'] as num?)?.toInt(),
      source: (json['source'] as String?) ?? 'Comunidad',
      equipmentSeries: series,
      trafficLightCode: json['traffic_light_code'] as String?,
      notes: json['notes'] as String?,
      confirmationsCount: (json['confirmations_count'] as num?)?.toInt() ?? 0,
      submittedBy: json['submitted_by'] as String?,
      reviewedBy: json['reviewed_by'] as String?,
      reviewedAt: _parseDate(json['reviewed_at']),
      rejectionReason: json['rejection_reason'] as String?,
      verifiedAt: _parseDate(json['verified_at']),
      createdAt: _parseDate(json['created_at']) ?? DateTime.now().toUtc(),
      updatedAt: _parseDate(json['updated_at']) ?? DateTime.now().toUtc(),
      deletedAt: _parseDate(json['deleted_at']),
      isSynced: isSynced,
    );
  }

  Map<String, dynamic> toJson({bool forInsert = false}) {
    final map = <String, dynamic>{
      'id': id,
      'legacy_id': legacyId,
      'legacy_dup_id': legacyDupId,
      'type': type.dbValue,
      'status': status.dbValue,
      'moderation_status': moderationStatus.dbValue,
      'lat': lat,
      'lng': lng,
      'province': province,
      'department': department,
      'locality': locality,
      'neighborhood': neighborhood,
      'address': address,
      'route': route,
      'kilometer': kilometer,
      'max_speed_kmh': maxSpeedKmh,
      'direction': direction.dbValue,
      'direction_detail': directionDetail,
      'heading_deg': headingDeg,
      'source': source,
      'equipment_series': equipmentSeries,
      'traffic_light_code': trafficLightCode,
      'notes': notes,
    };

    if (!forInsert) {
      map['confirmations_count'] = confirmationsCount;
      map['submitted_by'] = submittedBy;
      map['reviewed_by'] = reviewedBy;
      map['reviewed_at'] = reviewedAt?.toUtc().toIso8601String();
      map['rejection_reason'] = rejectionReason;
      map['verified_at'] = verifiedAt?.toUtc().toIso8601String();
      map['created_at'] = createdAt.toUtc().toIso8601String();
      map['updated_at'] = updatedAt.toUtc().toIso8601String();
      map['deleted_at'] = deletedAt?.toUtc().toIso8601String();
    } else if (submittedBy != null) {
      map['submitted_by'] = submittedBy;
    }

    return map;
  }

  factory Camera.fromSqliteMap(Map<String, Object?> map) {
    final seriesRaw = map['equipment_series'] as String?;
    final List<String> series;
    if (seriesRaw != null && seriesRaw.isNotEmpty) {
      final decoded = jsonDecode(seriesRaw);
      series = decoded is List
          ? decoded.map((e) => e.toString()).toList(growable: false)
          : const [];
    } else {
      series = const [];
    }

    return Camera(
      id: map['id'] as String,
      legacyId: map['legacy_id'] as String?,
      legacyDupId: map['legacy_dup_id'] as String?,
      type: CameraType.fromDb(map['type'] as String?),
      status: CameraStatus.fromDb(map['status'] as String?),
      moderationStatus:
          ModerationStatus.fromDb(map['moderation_status'] as String?),
      lat: (map['lat'] as num).toDouble(),
      lng: (map['lng'] as num).toDouble(),
      province: map['province'] as String,
      department: map['department'] as String?,
      locality: map['locality'] as String,
      neighborhood: map['neighborhood'] as String?,
      address: map['address'] as String,
      route: map['route'] as String?,
      kilometer: (map['kilometer'] as num?)?.toDouble(),
      maxSpeedKmh: map['max_speed_kmh'] as int?,
      direction: CameraDirection.fromDb(map['direction'] as String?),
      directionDetail: map['direction_detail'] as String?,
      headingDeg: map['heading_deg'] as int?,
      source: map['source'] as String,
      equipmentSeries: series,
      trafficLightCode: map['traffic_light_code'] as String?,
      notes: map['notes'] as String?,
      confirmationsCount: (map['confirmations_count'] as int?) ?? 0,
      submittedBy: map['submitted_by'] as String?,
      reviewedBy: map['reviewed_by'] as String?,
      reviewedAt: _parseDate(map['reviewed_at']),
      rejectionReason: map['rejection_reason'] as String?,
      verifiedAt: _parseDate(map['verified_at']),
      createdAt: _parseDate(map['created_at']) ?? DateTime.now().toUtc(),
      updatedAt: _parseDate(map['updated_at']) ?? DateTime.now().toUtc(),
      deletedAt: _parseDate(map['deleted_at']),
      isSynced: ((map['is_synced'] as int?) ?? 1) == 1,
    );
  }

  Map<String, Object?> toSqliteMap() {
    return {
      'id': id,
      'legacy_id': legacyId,
      'legacy_dup_id': legacyDupId,
      'type': type.dbValue,
      'status': status.dbValue,
      'moderation_status': moderationStatus.dbValue,
      'lat': lat,
      'lng': lng,
      'province': province,
      'department': department,
      'locality': locality,
      'neighborhood': neighborhood,
      'address': address,
      'route': route,
      'kilometer': kilometer,
      'max_speed_kmh': maxSpeedKmh,
      'direction': direction.dbValue,
      'direction_detail': directionDetail,
      'heading_deg': headingDeg,
      'source': source,
      'equipment_series': jsonEncode(equipmentSeries),
      'traffic_light_code': trafficLightCode,
      'notes': notes,
      'confirmations_count': confirmationsCount,
      'submitted_by': submittedBy,
      'reviewed_by': reviewedBy,
      'reviewed_at': reviewedAt?.toUtc().toIso8601String(),
      'rejection_reason': rejectionReason,
      'verified_at': verifiedAt?.toUtc().toIso8601String(),
      'created_at': createdAt.toUtc().toIso8601String(),
      'updated_at': updatedAt.toUtc().toIso8601String(),
      'deleted_at': deletedAt?.toUtc().toIso8601String(),
      'is_synced': isSynced ? 1 : 0,
    };
  }

  static DateTime? _parseDate(Object? value) {
    if (value == null) return null;
    if (value is DateTime) return value.toUtc();
    if (value is String && value.isNotEmpty) {
      return DateTime.tryParse(value)?.toUtc();
    }
    return null;
  }
}

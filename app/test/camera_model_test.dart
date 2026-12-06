import 'package:flutter_test/flutter_test.dart';
import 'package:mapa_camaras_ar/domain/models/camera.dart';

void main() {
  group('Camera model serialization', () {
    test('roundtrip JSON y SQLite conserva campos estructurados', () {
      final json = <String, dynamic>{
        'id': 'f7c81154-2b25-5625-9514-6d47d96f0e44',
        'legacy_id': 'lp-25',
        'legacy_dup_id': null,
        'type': 'radar_velocidad',
        'status': 'activa',
        'moderation_status': 'approved',
        'lat': -34.852286,
        'lng': -58.083953,
        'province': 'Buenos Aires',
        'department': 'La Plata',
        'locality': 'Villa Elisa',
        'neighborhood': 'Villa Elisa',
        'address': 'RP14 Cno. Centenario km 17,5',
        'route': 'RP14',
        'kilometer': 17.5,
        'max_speed_kmh': 60,
        'direction': 'ambos',
        'direction_detail': 'Ambos sentidos · Máx 60',
        'heading_deg': null,
        'source': 'InfraccionesBA PBA · Series 213 / 214',
        'equipment_series': ['213', '214'],
        'traffic_light_code': null,
        'notes': null,
        'confirmations_count': 3,
        'verified_at': '2026-12-06T00:00:00Z',
        'created_at': '2026-12-06T00:00:00Z',
        'updated_at': '2026-12-06T00:00:00Z',
        'deleted_at': null,
      };

      final camera = Camera.fromJson(json);
      expect(camera.type, CameraType.radarVelocidad);
      expect(camera.route, 'RP14');
      expect(camera.kilometer, 17.5);
      expect(camera.maxSpeedKmh, 60);
      expect(camera.equipmentSeries, ['213', '214']);

      final sqliteMap = camera.toSqliteMap();
      final restored = Camera.fromSqliteMap(sqliteMap);
      expect(restored.id, camera.id);
      expect(restored.legacyId, 'lp-25');
      expect(restored.equipmentSeries, ['213', '214']);
      expect(restored.confirmationsCount, 3);
      expect(restored.isSynced, isTrue);
    });
  });
}

import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';
import 'package:mapa_camaras_ar/core/utils/geo_utils.dart';
import 'package:mapa_camaras_ar/domain/models/camera.dart';

void main() {
  group('GeoUtils', () {
    test('distanceMeters calcula distancia coherente entre dos puntos cercanos', () {
      const a = LatLng(-34.883740, -58.044010);
      const b = LatLng(-34.883745, -58.044015);
      final meters = GeoUtils.distanceMeters(a, b);
      expect(meters, greaterThan(0.1));
      expect(meters, lessThan(2.0));
    });

    test('bearingDegrees devuelve rumbo norte cercano a 0 y este cercano a 90', () {
      const origin = LatLng(-34.92, -57.95);
      const north = LatLng(-34.90, -57.95);
      const east = LatLng(-34.92, -57.93);

      expect(GeoUtils.bearingDegrees(origin, north), 0);
      expect(GeoUtils.bearingDegrees(origin, east), inInclusiveRange(88, 92));
    });

    test('isInsideArgentina valida correctamente dentro y fuera del país', () {
      expect(GeoUtils.isInsideArgentina(const LatLng(-34.918, -57.965)), isTrue);
      expect(GeoUtils.isInsideArgentina(const LatLng(-31.420, -64.188)), isTrue);
      expect(GeoUtils.isInsideArgentina(const LatLng(40.416, -3.703)), isFalse);
    });

    test('findNearest detecta posible duplicado dentro de 35 metros', () {
      final now = DateTime.utc(2026, 12, 6);
      final existing = Camera(
        id: '1',
        type: CameraType.radarVelocidad,
        status: CameraStatus.activa,
        moderationStatus: ModerationStatus.approved,
        lat: -34.883740,
        lng: -58.044010,
        province: 'Buenos Aires',
        locality: 'City Bell',
        address: 'Belgrano y 480',
        direction: CameraDirection.descendente,
        source: 'InfraccionesBA PBA',
        createdAt: now,
        updatedAt: now,
      );

      final match = GeoUtils.findNearest(
        const LatLng(-34.883745, -58.044015),
        [existing],
        maxDistanceMeters: 35,
      );
      expect(match, isNotNull);
      expect(match!.camera.id, '1');
      expect(match.distanceMeters, lessThan(5));
    });
  });
}

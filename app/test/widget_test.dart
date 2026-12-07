import 'package:flutter_test/flutter_test.dart';
import 'package:mapa_camaras_ar/core/constants/argentina_provinces.dart';
import 'package:mapa_camaras_ar/domain/models/camera.dart';
import 'package:mapa_camaras_ar/domain/models/camera_filter.dart';

void main() {
  test('ArgentinaProvinces incluye las 24 jurisdicciones', () {
    expect(ArgentinaProvinces.all.length, 24);
    expect(ArgentinaProvinces.findByName('Buenos Aires'), isNotNull);
    expect(ArgentinaProvinces.findByName('CABA'), isNotNull);
  });

  test('CameraFilter filtra por provincia, tipo y texto', () {
    final now = DateTime.utc(2026, 12, 6);
    final cam = Camera(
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

    const filterMatch = CameraFilter(
      province: 'Buenos Aires',
      type: CameraType.radarVelocidad,
      query: 'belgrano',
    );
    const filterMiss = CameraFilter(province: 'Córdoba');

    expect(filterMatch.matches(cam), isTrue);
    expect(filterMiss.matches(cam), isFalse);
  });

  test('Camera.subtitle omite velocidad cuando includeSpeed es false', () {
    final now = DateTime.utc(2026, 12, 6);
    final cam = Camera(
      id: '1',
      type: CameraType.radarVelocidad,
      status: CameraStatus.activa,
      moderationStatus: ModerationStatus.approved,
      lat: -34.883740,
      lng: -58.044010,
      province: 'Buenos Aires',
      locality: 'City Bell',
      address: 'Belgrano y 480',
      maxSpeedKmh: 60,
      direction: CameraDirection.descendente,
      source: 'InfraccionesBA PBA',
      createdAt: now,
      updatedAt: now,
    );

    expect(cam.displaySubtitle, 'Radar de velocidad · City Bell · Máx 60 km/h');
    expect(cam.subtitle(includeSpeed: false), 'Radar de velocidad · City Bell');
  });
}

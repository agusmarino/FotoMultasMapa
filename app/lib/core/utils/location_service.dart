import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';

/// Resultado al solicitar la ubicación GPS actual del dispositivo.
class LocationLookupResult {
  const LocationLookupResult._({
    this.point,
    this.errorMessage,
  });

  const LocationLookupResult.success(LatLng point)
      : this._(point: point);

  const LocationLookupResult.failure(String message)
      : this._(errorMessage: message);

  final LatLng? point;
  final String? errorMessage;

  bool get isSuccess => point != null;
}

/// Helper compartido para permisos y obtención de coordenadas GPS.
class LocationService {
  LocationService._();

  static Future<LocationLookupResult> getCurrentPoint({
    LocationAccuracy accuracy = LocationAccuracy.high,
  }) async {
    try {
      final serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        return const LocationLookupResult.failure(
          'Activá el servicio de ubicación para usar tu GPS.',
        );
      }

      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        return const LocationLookupResult.failure(
          'Permiso de ubicación denegado.',
        );
      }

      final pos = await Geolocator.getCurrentPosition(
        locationSettings: LocationSettings(accuracy: accuracy),
      );
      return LocationLookupResult.success(
        LatLng(pos.latitude, pos.longitude),
      );
    } catch (e) {
      return LocationLookupResult.failure(
        'No se pudo obtener la ubicación: $e',
      );
    }
  }
}

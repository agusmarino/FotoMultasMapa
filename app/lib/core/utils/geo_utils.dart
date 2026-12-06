import 'dart:math' as math;

import 'package:latlong2/latlong.dart';

import '../../domain/models/camera.dart';

class NearbyMatch {
  const NearbyMatch({
    required this.camera,
    required this.distanceMeters,
  });

  final Camera camera;
  final double distanceMeters;
}

class GeoUtils {
  GeoUtils._();

  static const double _earthRadiusMeters = 6371000.0;

  static double distanceMeters(LatLng a, LatLng b) {
    final lat1 = _toRadians(a.latitude);
    final lat2 = _toRadians(b.latitude);
    final dLat = _toRadians(b.latitude - a.latitude);
    final dLng = _toRadians(b.longitude - a.longitude);

    final sinDLat = math.sin(dLat / 2.0);
    final sinDLng = math.sin(dLng / 2.0);
    final h = sinDLat * sinDLat +
        math.cos(lat1) * math.cos(lat2) * sinDLng * sinDLng;
    final c = 2.0 * math.atan2(math.sqrt(h), math.sqrt(1.0 - h));
    return _earthRadiusMeters * c;
  }

  /// Rumbo inicial en grados [0, 360) desde [from] hacia [to].
  /// Base para alertas direccionales en Etapa 2 (modo conducción).
  static int bearingDegrees(LatLng from, LatLng to) {
    final lat1 = _toRadians(from.latitude);
    final lat2 = _toRadians(to.latitude);
    final dLng = _toRadians(to.longitude - from.longitude);

    final y = math.sin(dLng) * math.cos(lat2);
    final x = math.cos(lat1) * math.sin(lat2) -
        math.sin(lat1) * math.cos(lat2) * math.cos(dLng);
    final brng = math.atan2(y, x) * 180.0 / math.pi;
    return ((brng + 360.0) % 360.0).round() % 360;
  }

  static bool isInsideArgentina(LatLng point) {
    return point.latitude >= -56.0 &&
        point.latitude <= -21.0 &&
        point.longitude >= -74.0 &&
        point.longitude <= -53.0;
  }

  static NearbyMatch? findNearest(
    LatLng point,
    Iterable<Camera> cameras, {
    double maxDistanceMeters = double.infinity,
  }) {
    NearbyMatch? best;
    for (final cam in cameras) {
      final d = distanceMeters(point, cam.latLng);
      if (d <= maxDistanceMeters && (best == null || d < best.distanceMeters)) {
        best = NearbyMatch(camera: cam, distanceMeters: d);
      }
    }
    return best;
  }

  static double _toRadians(double deg) => deg * math.pi / 180.0;
}

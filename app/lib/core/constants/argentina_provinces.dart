import 'package:latlong2/latlong.dart';

class ProvinceViewport {
  const ProvinceViewport({
    required this.name,
    required this.center,
    required this.zoom,
  });

  final String name;
  final LatLng center;
  final double zoom;
}

class ArgentinaProvinces {
  ArgentinaProvinces._();

  static const LatLng argentinaCenter = LatLng(-38.4161, -63.6167);
  static const LatLng laPlataCenter = LatLng(-34.918, -57.965);

  static const List<ProvinceViewport> all = [
    ProvinceViewport(
      name: 'Buenos Aires',
      center: LatLng(-36.6769, -60.5588),
      zoom: 6.5,
    ),
    ProvinceViewport(
      name: 'CABA',
      center: LatLng(-34.6037, -58.3816),
      zoom: 12.0,
    ),
    ProvinceViewport(
      name: 'Catamarca',
      center: LatLng(-28.4696, -65.7795),
      zoom: 7.5,
    ),
    ProvinceViewport(
      name: 'Chaco',
      center: LatLng(-26.3864, -60.7658),
      zoom: 7.5,
    ),
    ProvinceViewport(
      name: 'Chubut',
      center: LatLng(-43.6846, -68.5268),
      zoom: 6.5,
    ),
    ProvinceViewport(
      name: 'Córdoba',
      center: LatLng(-31.4201, -64.1888),
      zoom: 7.5,
    ),
    ProvinceViewport(
      name: 'Corrientes',
      center: LatLng(-28.7743, -58.0825),
      zoom: 7.5,
    ),
    ProvinceViewport(
      name: 'Entre Ríos',
      center: LatLng(-32.0589, -59.2014),
      zoom: 7.5,
    ),
    ProvinceViewport(
      name: 'Formosa',
      center: LatLng(-24.8949, -59.9324),
      zoom: 7.5,
    ),
    ProvinceViewport(
      name: 'Jujuy',
      center: LatLng(-23.3201, -65.7643),
      zoom: 8.0,
    ),
    ProvinceViewport(
      name: 'La Pampa',
      center: LatLng(-37.1316, -65.4466),
      zoom: 7.0,
    ),
    ProvinceViewport(
      name: 'La Rioja',
      center: LatLng(-29.6858, -67.1817),
      zoom: 7.5,
    ),
    ProvinceViewport(
      name: 'Mendoza',
      center: LatLng(-34.6299, -68.5831),
      zoom: 7.0,
    ),
    ProvinceViewport(
      name: 'Misiones',
      center: LatLng(-26.8754, -54.6517),
      zoom: 7.8,
    ),
    ProvinceViewport(
      name: 'Neuquén',
      center: LatLng(-38.6418, -70.1186),
      zoom: 7.2,
    ),
    ProvinceViewport(
      name: 'Río Negro',
      center: LatLng(-40.4058, -67.2293),
      zoom: 6.8,
    ),
    ProvinceViewport(
      name: 'Salta',
      center: LatLng(-24.7821, -65.4232),
      zoom: 7.2,
    ),
    ProvinceViewport(
      name: 'San Juan',
      center: LatLng(-30.8654, -68.8895),
      zoom: 7.5,
    ),
    ProvinceViewport(
      name: 'San Luis',
      center: LatLng(-33.7577, -66.0281),
      zoom: 7.5,
    ),
    ProvinceViewport(
      name: 'Santa Cruz',
      center: LatLng(-48.8155, -69.9558),
      zoom: 6.5,
    ),
    ProvinceViewport(
      name: 'Santa Fe',
      center: LatLng(-30.7069, -60.9498),
      zoom: 7.0,
    ),
    ProvinceViewport(
      name: 'Santiago del Estero',
      center: LatLng(-27.7824, -63.2524),
      zoom: 7.2,
    ),
    ProvinceViewport(
      name: 'Tierra del Fuego',
      center: LatLng(-54.2500, -67.7500),
      zoom: 7.5,
    ),
    ProvinceViewport(
      name: 'Tucumán',
      center: LatLng(-26.9478, -65.3648),
      zoom: 8.5,
    ),
  ];

  static List<String> get names => all.map((e) => e.name).toList(growable: false);

  static ProvinceViewport? findByName(String name) {
    for (final p in all) {
      if (p.name == name) return p;
    }
    return null;
  }
}
